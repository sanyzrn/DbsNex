import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'notebook_book.dart';
import 'notebook_catalog.dart';
import 'notebook_projections.dart';

/// One actual due item scheduled for today, overdue, or upcoming from a
/// specific user notebook.
class NotebookTodayItem {
  const NotebookTodayItem({
    required this.book,
    required this.entry,
    required this.due,
    this.timeText,
  });

  final NotebookBook book;
  final NotebookCatalogEntry entry;
  final ModuleDue due;
  final String? timeText;

  /// Stable key unique across books, records, and multiple due fields on the
  /// same record (for example `fitting` and `delivery`).
  String get uniqueKey => '${book.id}:${due.id}';

  String dueLabel(BuildContext context) {
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    final label = persian ? due.labelFa : due.labelEn;
    if (label != null && label.trim().isNotEmpty) return label.trim();
    return persian ? 'موعد' : 'Due';
  }

  String displayTitle(BuildContext context) {
    final title = due.title.trim();
    return title.isNotEmpty ? title : entry.label(context);
  }
}

/// Three due-date buckets surfaced on the Notebooks desk: today, overdue (past
/// 90 days), and upcoming (next 7 days).
typedef NotebookDeskBuckets = ({
  List<NotebookTodayItem> today,
  List<NotebookTodayItem> overdue,
  List<NotebookTodayItem> upcoming,
});

/// Loads all actual due items for [today] across [books].
Future<List<NotebookTodayItem>> loadNotebookTodayItems(
  NexModuleStore rootStore,
  List<NotebookBook> books,
  NotebookCatalog catalog, {
  DateTime? now,
}) async {
  final moment = now ?? DateTime.now();
  final day = DateTime(moment.year, moment.month, moment.day);
  final items = <NotebookTodayItem>[];

  for (final book in books) {
    final entry = catalog.entryFor(book.familyId, book.templateKey);
    if (entry == null) continue;
    final bookStore = NotebookBookStore(
      rootStore,
      bookId: book.id,
      familyId: book.familyId,
      bookName: book.name,
    );
    final pages = await bookStore.list('page');
    if (pages.isEmpty) continue;
    final effective = await notebookEffectiveTemplates([
      entry.template,
    ], bookStore);
    final dues = duesBetween(pages, effective, day, day);
    if (dues.isEmpty) continue;

    final pagesById = {for (final page in pages) page.id: page};
    final tplByKey = {for (final tpl in effective) tpl.key: tpl};
    for (final due in dues) {
      final page = pagesById[due.recordId];
      final tpl = page == null ? null : tplByKey[page.body['template']];
      final timeText = (page != null && tpl != null)
          ? _firstTimeValue(tpl, page.body)
          : null;
      items.add(
        NotebookTodayItem(
          book: book,
          entry: entry,
          due: due,
          timeText: timeText,
        ),
      );
    }
  }

  items.sort(_compareSameDay);
  return items;
}

/// Loads due items for Today's desk across three actionable horizons:
/// - `today`: due on [now]'s calendar day
/// - `overdue`: unfinished dues in the past 90 days before today
/// - `upcoming`: unfinished dues in the next 7 days after today
Future<NotebookDeskBuckets> loadNotebookDeskBuckets(
  NexModuleStore rootStore,
  List<NotebookBook> books,
  NotebookCatalog catalog, {
  DateTime? now,
}) async {
  final moment = now ?? DateTime.now();
  final day = DateTime(moment.year, moment.month, moment.day);
  final from = day.subtract(const Duration(days: 90));
  final to = day.add(const Duration(days: 7));
  final today = <NotebookTodayItem>[];
  final overdue = <NotebookTodayItem>[];
  final upcoming = <NotebookTodayItem>[];

  for (final book in books) {
    final entry = catalog.entryFor(book.familyId, book.templateKey);
    if (entry == null) continue;
    final bookStore = NotebookBookStore(
      rootStore,
      bookId: book.id,
      familyId: book.familyId,
      bookName: book.name,
    );
    final pages = await bookStore.list('page');
    if (pages.isEmpty) continue;
    final effective = await notebookEffectiveTemplates([
      entry.template,
    ], bookStore);
    final dues = duesBetween(pages, effective, from, to);
    if (dues.isEmpty) continue;

    final pagesById = {for (final page in pages) page.id: page};
    final tplByKey = {for (final tpl in effective) tpl.key: tpl};
    for (final due in dues) {
      final page = pagesById[due.recordId];
      final tpl = page == null ? null : tplByKey[page.body['template']];
      final timeText = (page != null && tpl != null)
          ? _firstTimeValue(tpl, page.body)
          : null;
      final item = NotebookTodayItem(
        book: book,
        entry: entry,
        due: due,
        timeText: timeText,
      );
      if (due.at.isBefore(day)) {
        overdue.add(item);
      } else if (DateUtils.isSameDay(due.at, day)) {
        today.add(item);
      } else {
        upcoming.add(item);
      }
    }
  }

  today.sort(_compareSameDay);
  overdue.sort(_compareByDayThenSameDay);
  upcoming.sort(_compareByDayThenSameDay);
  return (today: today, overdue: overdue, upcoming: upcoming);
}

int _compareSameDay(NotebookTodayItem a, NotebookTodayItem b) {
  final ta = a.timeText ?? '';
  final tb = b.timeText ?? '';
  if (ta.isNotEmpty != tb.isNotEmpty) return ta.isNotEmpty ? -1 : 1;
  if (ta != tb) return ta.compareTo(tb);
  final bookCmp = a.book.name.compareTo(b.book.name);
  if (bookCmp != 0) return bookCmp;
  final titleCmp = a.due.title.compareTo(b.due.title);
  if (titleCmp != 0) return titleCmp;
  return a.due.id.compareTo(b.due.id);
}

int _compareByDayThenSameDay(NotebookTodayItem a, NotebookTodayItem b) {
  final dayCmp = a.due.at.compareTo(b.due.at);
  if (dayCmp != 0) return dayCmp;
  return _compareSameDay(a, b);
}

String? _firstTimeValue(NotebookTemplate template, Map<String, Object?> body) {
  for (final field in template.fields) {
    if (field.hidden || field.input != NotebookInput.time) continue;
    final raw = body[field.key];
    if (raw is String && raw.trim().isNotEmpty) return raw.trim();
  }
  return null;
}

enum _DeskTab { today, overdue, upcoming }

/// Compact "Today's desk" card shown at the top of the Notebooks home screen
/// so the user sees today's appointments, fittings, deliveries — plus overdue
/// and upcoming items one tap away — and reaches any exact page directly.
class NotebooksTodayDesk extends StatefulWidget {
  const NotebooksTodayDesk({
    super.key,
    required this.items,
    required this.today,
    required this.onOpenItem,
    this.overdueItems = const [],
    this.upcomingItems = const [],
  });

  final List<NotebookTodayItem> items;
  final List<NotebookTodayItem> overdueItems;
  final List<NotebookTodayItem> upcomingItems;
  final DateTime today;
  final ValueChanged<NotebookTodayItem> onOpenItem;

  @override
  State<NotebooksTodayDesk> createState() => _NotebooksTodayDeskState();
}

class _NotebooksTodayDeskState extends State<NotebooksTodayDesk> {
  static const _collapsedLimit = 4;
  bool _expanded = false;
  _DeskTab _tab = _DeskTab.today;

  @override
  void didUpdateWidget(NotebooksTodayDesk oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_tab == _DeskTab.overdue && widget.overdueItems.isEmpty) {
      _tab = _DeskTab.today;
      _expanded = false;
    } else if (_tab == _DeskTab.upcoming && widget.upcomingItems.isEmpty) {
      _tab = _DeskTab.today;
      _expanded = false;
    }
  }

  List<NotebookTodayItem> get _activeItems => switch (_tab) {
    _DeskTab.today => widget.items,
    _DeskTab.overdue => widget.overdueItems,
    _DeskTab.upcoming => widget.upcomingItems,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fa = Localizations.localeOf(context).languageCode == 'fa';
    final accent = nexModuleAccent(context, 'notebooks');
    final error = theme.colorScheme.error;
    final hasOtherTabs =
        widget.overdueItems.isNotEmpty || widget.upcomingItems.isNotEmpty;
    final active = _activeItems;
    final visible = _expanded || active.length <= _collapsedLimit
        ? active
        : active.take(_collapsedLimit).toList();
    final remaining = active.length - visible.length;
    final dateLabel = nexModuleDateLabel(context, widget.today);
    final todayDay = DateTime(
      widget.today.year,
      widget.today.month,
      widget.today.day,
    );

    if (widget.items.isEmpty && !hasOtherTabs) {
      return Container(
        key: const ValueKey('notebooks-today-desk'),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(NexRadius.lg),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: NexSpacing.md,
          vertical: NexSpacing.sm,
        ),
        child: Row(
          key: const ValueKey('notebooks-today-empty'),
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(NexRadius.sm),
              ),
              child: Icon(
                Icons.event_available_outlined,
                size: 16,
                color: accent,
              ),
            ),
            const SizedBox(width: NexSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fa ? 'میز کار امروز' : 'Today’s desk',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    fa
                        ? 'امروز نوبت، پرو یا تحویلی ثبت نشده است.'
                        : 'No appointments, fittings, or deliveries due today.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final headerColor = _tab == _DeskTab.overdue ? error : accent;

    return Container(
      key: const ValueKey('notebooks-today-desk'),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        border: Border.all(color: headerColor.withValues(alpha: 0.28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
              NexSpacing.xs,
            ),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: headerColor.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(NexRadius.sm),
                  ),
                  child: Icon(
                    _tab == _DeskTab.overdue
                        ? Icons.warning_amber_outlined
                        : _tab == _DeskTab.upcoming
                        ? Icons.date_range_outlined
                        : Icons.today_outlined,
                    size: 16,
                    color: headerColor,
                  ),
                ),
                const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fa ? 'میز کار امروز' : 'Today’s desk',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        dateLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!hasOtherTabs && widget.items.isNotEmpty)
                  Container(
                    key: const ValueKey('notebooks-today-count'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: NexSpacing.sm,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(NexRadius.pill),
                    ),
                    child: Text(
                      fa
                          ? '${nexDigits('${widget.items.length}', persian: true)} مورد'
                          : '${widget.items.length} due',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (hasOtherTabs)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(
                NexSpacing.md,
                0,
                NexSpacing.md,
                NexSpacing.xs,
              ),
              child: Row(
                children: [
                  _DeskTabPill(
                    key: const ValueKey('notebooks-desk-tab-today'),
                    label: fa
                        ? 'امروز (${nexDigits('${widget.items.length}', persian: true)})'
                        : 'Today (${widget.items.length})',
                    selected: _tab == _DeskTab.today,
                    color: accent,
                    onTap: () => setState(() {
                      _tab = _DeskTab.today;
                      _expanded = false;
                    }),
                  ),
                  if (widget.overdueItems.isNotEmpty) ...[
                    const SizedBox(width: NexSpacing.xs),
                    _DeskTabPill(
                      key: const ValueKey('notebooks-desk-tab-overdue'),
                      label: fa
                          ? 'عقب‌افتاده (${nexDigits('${widget.overdueItems.length}', persian: true)})'
                          : 'Overdue (${widget.overdueItems.length})',
                      selected: _tab == _DeskTab.overdue,
                      color: error,
                      onTap: () => setState(() {
                        _tab = _DeskTab.overdue;
                        _expanded = false;
                      }),
                    ),
                  ],
                  if (widget.upcomingItems.isNotEmpty) ...[
                    const SizedBox(width: NexSpacing.xs),
                    _DeskTabPill(
                      key: const ValueKey('notebooks-desk-tab-upcoming'),
                      label: fa
                          ? '۷ روز آینده (${nexDigits('${widget.upcomingItems.length}', persian: true)})'
                          : 'Next 7 days (${widget.upcomingItems.length})',
                      selected: _tab == _DeskTab.upcoming,
                      color: accent,
                      onTap: () => setState(() {
                        _tab = _DeskTab.upcoming;
                        _expanded = false;
                      }),
                    ),
                  ],
                ],
              ),
            ),
          if (active.isEmpty && _tab == _DeskTab.today)
            Padding(
              key: const ValueKey('notebooks-today-empty'),
              padding: const EdgeInsets.fromLTRB(
                NexSpacing.md,
                NexSpacing.xs,
                NexSpacing.md,
                NexSpacing.sm,
              ),
              child: Text(
                fa
                    ? 'امروز نوبت، پرو یا تحویلی ثبت نشده است.'
                    : 'No appointments, fittings, or deliveries due today.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else ...[
            for (var i = 0; i < visible.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  indent: NexSpacing.md,
                  endIndent: NexSpacing.md,
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.35,
                  ),
                ),
              _TodayDeskRow(
                item: visible[i],
                persian: fa,
                tab: _tab,
                today: todayDay,
                onTap: () => widget.onOpenItem(visible[i]),
              ),
            ],
            if (active.length > _collapsedLimit)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  NexSpacing.sm,
                  0,
                  NexSpacing.sm,
                  NexSpacing.xs,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    key: const ValueKey('notebooks-today-toggle'),
                    onPressed: () => setState(() => _expanded = !_expanded),
                    child: Text(
                      _expanded
                          ? (fa ? 'نمایش کمتر' : 'Show less')
                          : (fa
                                ? 'نمایش ${nexDigits('$remaining', persian: true)} مورد دیگر'
                                : 'Show $remaining more'),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _DeskTabPill extends StatelessWidget {
  const _DeskTabPill({
    super.key,
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? color.withValues(alpha: 0.14)
          : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(NexRadius.pill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: NexSpacing.sm,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(NexRadius.pill),
            border: selected
                ? Border.all(color: color.withValues(alpha: 0.45))
                : null,
          ),
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: selected ? color : theme.colorScheme.onSurfaceVariant,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _TodayDeskRow extends StatelessWidget {
  const _TodayDeskRow({
    required this.item,
    required this.persian,
    required this.tab,
    required this.today,
    required this.onTap,
  });

  final NotebookTodayItem item;
  final bool persian;
  final _DeskTab tab;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final accent = nexModuleAccent(context, item.book.familyId);
    final isOverdue = tab == _DeskTab.overdue;
    final rowAccent = isOverdue ? theme.colorScheme.error : accent;
    final title = item.displayTitle(context);
    final dueLabel = item.dueLabel(context);
    final keyPrefix = switch (tab) {
      _DeskTab.today => 'today',
      _DeskTab.overdue => 'overdue',
      _DeskTab.upcoming => 'upcoming',
    };
    final when = tab == _DeskTab.today
        ? null
        : nexDueWhen(l10n, item.due.at, today);
    final subtitleParts = <String>[
      item.book.name,
      if (item.timeText != null) nexDigits(item.timeText!, persian: persian),
      ?when,
    ];

    return InkWell(
      key: ValueKey('$keyPrefix-desk-item-${item.book.id}-${item.due.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: NexSpacing.md,
          vertical: NexSpacing.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 3.5,
              height: 36,
              decoration: BoxDecoration(
                color: rowAccent,
                borderRadius: BorderRadius.circular(NexRadius.pill),
              ),
            ),
            const SizedBox(width: NexSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: NexSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: rowAccent.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(NexRadius.pill),
                        ),
                        child: Text(
                          dueLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: rowAccent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        item.entry.template.icon,
                        size: 13,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          subtitleParts.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: isOverdue
                                ? theme.colorScheme.error
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: NexSpacing.xs),
            Icon(
              persian ? Icons.chevron_left : Icons.chevron_right,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
