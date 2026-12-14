import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'notebook_book.dart';
import 'notebook_catalog.dart';
import 'notebook_create_sheet.dart';
import 'notebook_projections.dart';
import 'notebooks_today_desk.dart';

typedef _BookSummary = ({
  NotebookBook book,
  NotebookCatalogEntry? entry,
  int pageCount,
  int todayCount,
  int overdueCount,
  String? insightEn,
  String? insightFa,
  List<ModuleRecord> activePages,
});

typedef _HomeData = ({
  List<_BookSummary> books,
  NotebookDeskBuckets desk,
  DateTime today,
});

typedef _SearchMatch = ({
  NotebookBook book,
  NotebookCatalogEntry entry,
  ModuleRecord record,
  String title,
  String snippet,
});

/// Home screen of the unified Notebooks module: Today's desk, pinned & active
/// notebooks shelf, cross-notebook entry search, and the 36-template creator.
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
  bool _showAllMatches = false;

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
    final day = DateTime(today.year, today.month, today.day);
    final overdueFrom = day.subtract(const Duration(days: 90));
    final books = await listNotebookBooks(widget.store);
    final summaries = <_BookSummary>[];

    for (final book in books) {
      final entry = widget.catalog.entryFor(book.familyId, book.templateKey);
      if (entry == null) {
        summaries.add((
          book: book,
          entry: null,
          pageCount: await notebookBookPageCount(widget.store, book),
          todayCount: 0,
          overdueCount: 0,
          insightEn: null,
          insightFa: null,
          activePages: const [],
        ));
        continue;
      }
      final bookStore = NotebookBookStore(
        widget.store,
        bookId: book.id,
        familyId: book.familyId,
        bookName: book.name,
      );
      final pages = await bookStore.list('page');
      final activePages = [
        for (final page in pages)
          if (page.body['archived'] != true) page,
      ];
      final effective = await notebookEffectiveTemplates([
        entry.template,
      ], bookStore);
      final tpl = effective.firstWhere(
        (t) => t.key == entry.templateKey,
        orElse: () => entry.template,
      );
      final dues = duesBetween(pages, effective, overdueFrom, day);
      var todayCount = 0;
      var overdueCount = 0;
      for (final due in dues) {
        if (due.at.isBefore(day)) {
          overdueCount++;
        } else if (DateUtils.isSameDay(due.at, day)) {
          todayCount++;
        }
      }
      final insight = _computeBookInsight(
        familyId: book.familyId,
        template: tpl,
        activePages: activePages,
        todayCount: todayCount,
        overdueCount: overdueCount,
        day: day,
      );
      summaries.add((
        book: book,
        entry: entry,
        pageCount: activePages.length,
        todayCount: todayCount,
        overdueCount: overdueCount,
        insightEn: insight?.en,
        insightFa: insight?.fa,
        activePages: activePages,
      ));
    }

    final desk = await loadNotebookDeskBuckets(
      widget.store,
      books,
      widget.catalog,
      now: today,
    );
    return (books: summaries, desk: desk, today: today);
  }

  ({String en, String fa})? _computeBookInsight({
    required String familyId,
    required NotebookTemplate template,
    required List<ModuleRecord> activePages,
    required int todayCount,
    required int overdueCount,
    required DateTime day,
  }) {
    if (activePages.isEmpty) return null;
    if (overdueCount > 0) {
      return (
        en: '$overdueCount overdue',
        fa: '${nexDigits('$overdueCount', persian: true)} مورد عقب‌افتاده',
      );
    }
    if (todayCount > 0) {
      return (
        en: '$todayCount due today',
        fa: '${nexDigits('$todayCount', persian: true)} مورد امروز',
      );
    }
    if (template.orderAmounts) {
      var open = 0;
      for (final page in activePages) {
        final settlement = notebookOrderSettlement(page.body);
        final outstanding = settlement.state == NotebookOrderState.unpaid
            ? settlement.total
            : settlement.balance;
        if (outstanding != null && outstanding > BigInt.zero) open++;
      }
      if (open > 0) {
        return (
          en: open == 1 ? '1 open balance' : '$open open balances',
          fa: '${nexDigits('$open', persian: true)} سفارش با مانده',
        );
      }
    }
    if (familyId == 'my_library') {
      final reading = activePages
          .where((p) => notebookText(p.body['state']) == 'reading')
          .length;
      if (reading > 0) {
        return (
          en: reading == 1
              ? '1 currently reading'
              : '$reading currently reading',
          fa: '${nexDigits('$reading', persian: true)} کتاب در حال خواندن',
        );
      }
    }
    final latestTitle = template.title(activePages.first.body);
    if (latestTitle.isNotEmpty) {
      return (en: latestTitle, fa: latestTitle);
    }
    return null;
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

  Future<void> _createBook({
    NotebookCatalogEntry? initialTemplate,
    String? initialFamilyId,
  }) async {
    final spec = await showCreateNotebookSheet(
      context,
      catalog: widget.catalog,
      initialTemplate: initialTemplate,
      initialFamilyId: initialFamilyId,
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

  Future<void> _openBookRecord(NotebookBook book, String recordId) async {
    await NotebookShelfModule.pushNotebookPage<void>(
      context,
      notebookBookRecordScreen(
        widget.store,
        book,
        widget.catalog,
        recordId: recordId,
      ),
    );
    _reload();
  }

  Future<void> _openTodayItem(NotebookTodayItem item) =>
      _openBookRecord(item.book, item.due.recordId);

  Future<void> _togglePin(NotebookBook book) async {
    await setNotebookBookPinned(widget.store, book, !book.pinned);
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
    final desk = data.desk;
    final theme = Theme.of(context);
    final totalPages = all.fold<int>(0, (sum, item) => sum + item.pageCount);
    final q = nexSearchFold(_query.trim()).toLowerCase();
    final usedFamilies = {for (final item in all) item.book.familyId};
    final visible = [
      for (final item in all)
        if ((_familyFilter == null || item.book.familyId == _familyFilter) &&
            (q.isEmpty || _matchesQuery(context, item.book, q)))
          item,
    ];
    final entryMatches = q.isEmpty
        ? const <_SearchMatch>[]
        : _searchEntries(all, q);
    final shownMatches = _showAllMatches
        ? entryMatches
        : entryMatches.take(8).toList();

    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        NexSpacing.md,
        NexSpacing.sm,
        NexSpacing.md,
        NexSpacing.xl * 3 + nexBottomInset(context),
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
              if (desk.overdue.isNotEmpty)
                _word('overdueChip', {
                  'count': nexDigits('${desk.overdue.length}', persian: fa),
                }),
              if (desk.today.isNotEmpty)
                _word('todayDueChip', {
                  'count': nexDigits('${desk.today.length}', persian: fa),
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
                fontWeight: FontWeight.w600,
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
            const SizedBox(height: NexSpacing.lg),
            Text(
              fa
                  ? 'کاوش ۶ خانواده (${nexDigits('${widget.catalog.templates.length}', persian: true)} قالب)'
                  : 'Explore ${widget.catalog.families.length} families (${widget.catalog.templates.length} templates)',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: NexSpacing.xs),
            _FamilyExplorerGrid(
              catalog: widget.catalog,
              persian: fa,
              onSelectFamily: (family) =>
                  unawaited(_createBook(initialFamilyId: family.id)),
            ),
          ] else ...[
            NotebooksTodayDesk(
              items: desk.today,
              overdueItems: desk.overdue,
              upcomingItems: desk.upcoming,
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
              onChanged: (value) => setState(() {
                _query = value;
                _showAllMatches = false;
              }),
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
            if (visible.isEmpty && entryMatches.isEmpty)
              NexEmptyState(
                icon: Icons.search_off_outlined,
                message: _word('noMatch'),
              )
            else ...[
              for (final item in visible)
                _NotebookBookCard(
                  summary: item,
                  persian: fa,
                  onOpen: () => unawaited(_openBook(item.book)),
                  onQuickAdd: () => unawaited(_openBookRecord(item.book, '')),
                  onTogglePin: () => unawaited(_togglePin(item.book)),
                  onRename: () => unawaited(_renameBook(item.book)),
                  onDelete: () => unawaited(_deleteBook(item.book)),
                ),
              if (entryMatches.isNotEmpty) ...[
                const SizedBox(height: NexSpacing.sm),
                Padding(
                  key: const ValueKey('notebooks-entry-matches'),
                  padding: const EdgeInsets.only(bottom: NexSpacing.xs),
                  child: Text(
                    fa
                        ? 'برگه‌های منطبق (${nexDigits('${entryMatches.length}', persian: true)})'
                        : 'Matching entries (${entryMatches.length})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                for (final match in shownMatches)
                  _CrossBookEntryMatchCard(
                    match: match,
                    persian: fa,
                    onTap: () =>
                        unawaited(_openBookRecord(match.book, match.record.id)),
                  ),
                if (entryMatches.length > 8)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: () =>
                          setState(() => _showAllMatches = !_showAllMatches),
                      child: Text(
                        _showAllMatches
                            ? (fa ? 'نمایش کمتر' : 'Show less')
                            : (fa
                                  ? 'نمایش همه (${nexDigits('${entryMatches.length}', persian: true)})'
                                  : 'Show all (${entryMatches.length})'),
                      ),
                    ),
                  ),
              ],
            ],
          ],
        ],
      ),
    );
  }

  bool _matchesQuery(BuildContext context, NotebookBook book, String q) {
    if (nexSearchFold(book.name).toLowerCase().contains(q)) return true;
    final entry = widget.catalog.entryFor(book.familyId, book.templateKey);
    if (entry == null) return false;
    return nexSearchFold(entry.template.en).toLowerCase().contains(q) ||
        nexSearchFold(entry.template.fa).toLowerCase().contains(q) ||
        nexSearchFold(entry.family.en).toLowerCase().contains(q) ||
        nexSearchFold(entry.family.fa).toLowerCase().contains(q);
  }

  List<_SearchMatch> _searchEntries(List<_BookSummary> summaries, String q) {
    final matches = <_SearchMatch>[];
    for (final summary in summaries) {
      if (_familyFilter != null && summary.book.familyId != _familyFilter) {
        continue;
      }
      final entry = summary.entry;
      if (entry == null) continue;
      for (final page in summary.activePages) {
        final snippet = _matchingSnippet(page.body, q);
        if (snippet == null) continue;
        final rawTitle = entry.template.title(page.body);
        final title = rawTitle.isEmpty
            ? entry.template.label.inContext(context)
            : rawTitle;
        matches.add((
          book: summary.book,
          entry: entry,
          record: page,
          title: title,
          snippet: snippet,
        ));
      }
    }
    return matches;
  }

  String? _matchingSnippet(Map<String, Object?> body, String q) {
    for (final part in _searchableParts(body)) {
      if (nexSearchFold(part).toLowerCase().contains(q)) {
        final clean = part.replaceAll(RegExp(r'\s+'), ' ').trim();
        return clean.length <= 72 ? clean : '${clean.substring(0, 71)}…';
      }
    }
    return null;
  }

  Iterable<String> _searchableParts(Object? value) sync* {
    if (value is String && value.trim().isNotEmpty) yield value;
    if (value is List) {
      for (final entry in value) {
        yield* _searchableParts(entry);
      }
    }
    if (value is Map) {
      for (final entry in value.entries) {
        if (!const {'template', 'id'}.contains(entry.key)) {
          yield* _searchableParts(entry.value);
        }
      }
    }
  }
}

class _FamilyExplorerGrid extends StatelessWidget {
  const _FamilyExplorerGrid({
    required this.catalog,
    required this.persian,
    required this.onSelectFamily,
  });

  final NotebookCatalog catalog;
  final bool persian;
  final ValueChanged<NotebookCatalogFamily> onSelectFamily;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 3 : 2;
        final spacing = NexSpacing.sm;
        final itemWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final family in catalog.families)
              SizedBox(
                width: itemWidth,
                child: Material(
                  color: theme.colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(NexRadius.lg),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('explore-family-${family.id}'),
                    onTap: () => onSelectFamily(family),
                    child: Container(
                      padding: const EdgeInsets.all(NexSpacing.sm),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(NexRadius.lg),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant.withValues(
                            alpha: 0.45,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: nexModuleAccent(
                                    context,
                                    family.id,
                                  ).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(
                                    NexRadius.sm,
                                  ),
                                ),
                                child: Icon(
                                  family.icon,
                                  size: 18,
                                  color: nexModuleAccent(context, family.id),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                persian
                                    ? '${nexDigits('${family.templates.length}', persian: true)} قالب'
                                    : '${family.templates.length}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: nexModuleAccent(context, family.id),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: NexSpacing.xs),
                          Text(
                            family.label(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            family.tagline(context),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _NotebookBookCard extends StatelessWidget {
  const _NotebookBookCard({
    required this.summary,
    required this.persian,
    required this.onOpen,
    required this.onQuickAdd,
    required this.onTogglePin,
    required this.onRename,
    required this.onDelete,
  });

  final _BookSummary summary;
  final bool persian;
  final VoidCallback onOpen;
  final VoidCallback onQuickAdd;
  final VoidCallback onTogglePin;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final book = summary.book;
    final entry = summary.entry;
    final accent = nexModuleAccent(context, book.familyId);
    final templateTitle = entry?.label(context) ?? book.templateKey;
    final familyTitle = entry?.family.label(context) ?? book.familyId;
    final pageCount = summary.pageCount;
    final pagesLabel = persian
        ? '${nexDigits('$pageCount', persian: true)} برگه'
        : (pageCount == 1 ? '1 page' : '$pageCount pages');
    final insight = persian ? summary.insightFa : summary.insightEn;
    final freshLabel =
        entry?.template.noun.fresh.inContext(context) ??
        (persian ? 'افزودن برگه' : 'New entry');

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
                color: book.pinned
                    ? accent.withValues(alpha: 0.42)
                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
              borderRadius: BorderRadius.circular(NexRadius.lg),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 4, color: accent),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        NexSpacing.sm,
                        NexSpacing.md,
                        NexSpacing.xs,
                        NexSpacing.md,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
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
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  children: [
                                    if (book.pinned) ...[
                                      Icon(
                                        Icons.push_pin,
                                        size: 14,
                                        color: accent,
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    Expanded(
                                      child: Text(
                                        book.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$templateTitle · $familyTitle',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                if (insight != null && insight.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    insight,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: summary.overdueCount > 0
                                          ? theme.colorScheme.error
                                          : accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: NexSpacing.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: NexSpacing.sm,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(
                                NexRadius.pill,
                              ),
                            ),
                            child: Text(
                              pagesLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            key: ValueKey('notebook-book-add-${book.id}'),
                            tooltip: freshLabel,
                            visualDensity: VisualDensity.compact,
                            icon: Icon(Icons.add_circle_outline, color: accent),
                            onPressed: onQuickAdd,
                          ),
                          NexPopupMenuButton<String>(
                            key: ValueKey('notebook-book-menu-${book.id}'),
                            onSelected: (action) {
                              if (action == 'pin') onTogglePin();
                              if (action == 'add') onQuickAdd();
                              if (action == 'rename') onRename();
                              if (action == 'delete') onDelete();
                            },
                            itemBuilder: (context) => [
                              nexMenuItem(
                                value: 'pin',
                                icon: book.pinned
                                    ? Icons.push_pin
                                    : Icons.push_pin_outlined,
                                label: book.pinned
                                    ? (persian ? 'برداشتن سنجاق' : 'Unpin')
                                    : (persian
                                          ? 'سنجاق به بالا'
                                          : 'Pin to top'),
                              ),
                              nexMenuItem(
                                value: 'add',
                                icon: Icons.add_circle_outline,
                                label: freshLabel,
                              ),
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CrossBookEntryMatchCard extends StatelessWidget {
  const _CrossBookEntryMatchCard({
    required this.match,
    required this.persian,
    required this.onTap,
  });

  final _SearchMatch match;
  final bool persian;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = nexModuleAccent(context, match.book.familyId);
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.xs),
      child: Material(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(NexRadius.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey(
            'notebook-entry-match-${match.book.id}-${match.record.id}',
          ),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: NexSpacing.md,
              vertical: NexSpacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(NexRadius.md),
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Icon(match.entry.template.icon, size: 18, color: accent),
                const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        match.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${match.book.name} · ${match.snippet}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  persian ? Icons.chevron_left : Icons.chevron_right,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
